import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/network/member_api.dart';
import '../../auth/data/consent_service.dart';
import '../../auth/data/google_auth_client.dart';
import '../../auth/data/kakao_auth_client.dart';
import '../../auth/data/models/login_method.dart';
import '../../auth/data/token_storage.dart';
import '../../mypage/data/models/my_profile.dart';
import '../../room/data/weather_region_store.dart';
import 'models/settings_account.dart';

/// 설정 화면이 쓰는 기능 모음. 화면은 이 틀만 알아요.
/// 테스트에서는 가짜 서비스를 넣어서 서버 없이 화면을 확인해요.
abstract class SettingsService {
  /// 내 계정 정보. 로그인도 비회원도 아니면 [SettingsLoginRequiredException]
  Future<SettingsAccount> load();

  /// 앱 버전 (예: 1.0.0)
  Future<String> appVersion();

  /// 로그아웃. 서버 요청이 실패해도 기기의 토큰은 지워요.
  Future<void> logout();

  /// 비밀번호 변경. 실패하면 [PasswordChangeException]
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// 회원 탈퇴. 카카오·구글은 탈퇴 전에 한 번 더 로그인해서 본인 확인을 해요.
  /// 그 로그인을 취소하면 false를 돌려줘요. (탈퇴하지 않음)
  /// 자체 계정은 [password]가 필요해요.
  Future<bool> withdraw(SettingsAccount account, {String? password});

  /// 날씨 맞춤 배경 지역. 꺼져 있으면 null
  Future<WeatherRegion?> readWeatherRegion(SettingsAccount account);

  /// 날씨 맞춤 배경 지역 저장. null이면 날씨 맞춤 배경을 꺼요.
  /// 실패하면 [SettingsException]
  Future<void> saveWeatherRegion(
    SettingsAccount account,
    WeatherRegion? region,
  );

  /// AI 사진 분석 동의 켜고 끄기. 실패하면 [SettingsException]
  Future<void> setAiPhotoConsent(bool agreed);
}

/// 화면에 그대로 보여줄 수 있는 오류
class SettingsException implements Exception {
  const SettingsException([this.message = '요청을 처리하지 못했어요.']);

  final String message;

  @override
  String toString() => message;
}

/// 로그인하지 않은 상태에서 설정을 열었을 때
class SettingsLoginRequiredException implements Exception {
  const SettingsLoginRequiredException();
}

/// 비밀번호 변경 실패. [isCurrentPasswordWrong]이면 현재 비밀번호 칸 아래에 보여줘요.
class PasswordChangeException extends SettingsException {
  const PasswordChangeException(
    super.message, {
    this.isCurrentPasswordWrong = false,
  });

  final bool isCurrentPasswordWrong;
}

/// 실제 서버를 쓰는 설정 서비스
///
/// - 회원: GET /api/v1/members/me, POST /auth/logout, PUT /auth/password, DELETE /members/me
/// - AI 사진 분석 동의: POST /members/me/consents, DELETE /members/me/consents/AI_PHOTO
/// - 비회원: 로그인 토큰이 기기의 다른 자리(guest.)에 있어요. 탈퇴만 해요.
class ApiSettingsService implements SettingsService {
  ApiSettingsService({
    MemberApi? api,
    MemberApi? guestApi,
    KakaoAuthClient? kakaoAuthClient,
    GoogleAuthClient? googleAuthClient,
    Future<String> Function()? readAppVersion,
    WeatherRegionStore weatherRegionStore = const WeatherRegionStore(),
  }) : _api = api ?? memberApi,
       _weatherRegions = weatherRegionStore,
       // 비회원 탈퇴 한 번만 쓰는 연결이에요. 비회원 방 화면과 동시에 쓰지 않아요.
       _guestApi = guestApi ?? MemberApi(tokens: TokenStorage.guest()),
       _kakao = kakaoAuthClient ?? KakaoAuthClient(),
       _google = googleAuthClient ?? GoogleAuthClient(),
       _readAppVersion = readAppVersion ?? _packageVersion;

  static const mePath = '/api/v1/members/me';
  static const passwordPath = '/api/v1/auth/password';

  final MemberApi _api;
  final MemberApi _guestApi;
  final KakaoAuthClient _kakao;
  final GoogleAuthClient _google;
  final Future<String> Function() _readAppVersion;
  final WeatherRegionStore _weatherRegions;

  static Future<String> _packageVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  @override
  Future<SettingsAccount> load() async {
    if (await _api.hasSession) {
      try {
        final me = await _api.request('GET', mePath);
        final nickname = me is Map ? me['nickname'] as String? : null;
        final memberId = me is Map ? me['memberId'] : null;
        return SettingsAccount.member(
          nickname: nickname ?? '',
          loginMethod: await _api.tokens.getLoginMethod(),
          memberId: memberId is num ? memberId.toInt() : null,
          profileImageUrl: MyProfile.profileImageUrlOf(me),
          aiPhotoConsented: ConsentStatus.fromMe(me)?.aiPhotoConsented,
        );
      } on MemberApiException catch (e) {
        // 로그인 유지 기간(14일)이 지나 갱신이 거절되면 MemberApi가 기기의 토큰을 지워요.
        // 그때는 오류가 아니라 '로그인이 풀린 상태'라서 로그인 안내를 보여줘요.
        if (!await _api.hasSession) {
          throw const SettingsLoginRequiredException();
        }
        throw SettingsException(e.message);
      }
    }
    // TODO(guest): 비회원 서버 계정은 날씨 지역을 쓸 때만 생겨요. 그래서 보통 비회원은
    //   여기서 로그인 안내를 보게 돼요. 비회원 여부를 기기에서 어떻게 알지는
    //   온보딩 담당과 정하는 중이라, 정해지면 그 값으로 비회원 화면을 보여주기
    if (await _guestApi.hasSession) return const SettingsAccount.guest();
    throw const SettingsLoginRequiredException();
  }

  @override
  Future<String> appVersion() => _readAppVersion();

  // 날씨 지역은 서버가 아니라 기기에 저장해요. (방 화면과 같은 WeatherRegionStore)
  // 회원은 회원 번호 자리, 비회원은 비회원 자리에 따로 저장돼요.

  @override
  Future<WeatherRegion?> readWeatherRegion(SettingsAccount account) async {
    if (!account.isGuest && account.memberId == null) return null;
    return _weatherRegions.read(memberId: account.memberId);
  }

  @override
  Future<void> saveWeatherRegion(
    SettingsAccount account,
    WeatherRegion? region,
  ) async {
    // 회원 번호를 모르면 비회원 자리에 잘못 저장될 수 있어서 막아요.
    if (!account.isGuest && account.memberId == null) {
      throw const SettingsException();
    }
    try {
      await _weatherRegions.save(region, memberId: account.memberId);
    } catch (_) {
      throw const SettingsException('지역을 저장하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
  }

  @override
  Future<void> setAiPhotoConsent(bool agreed) async {
    try {
      await ConsentService(api: _api).setAiPhoto(agreed);
    } on MemberApiException catch (e) {
      throw SettingsException(e.message);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _api.logout();
    } on MemberApiException {
      // 기기의 토큰은 이미 지워졌어요. (MemberApi.logout의 finally)
      throw const SettingsException('기기에서는 로그아웃했어요. 서버 연결은 확인하지 못했어요.');
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final body = await _api.request(
        'PUT',
        passwordPath,
        data: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
      // 다른 기기는 로그아웃되고, 이 기기는 응답의 새 토큰으로 바꿔야 해요.
      if (body case {
        'accessToken': final String access,
        'refreshToken': final String refresh,
      }) {
        await _api.tokens.saveTokens(
          accessToken: access,
          refreshToken: refresh,
        );
      }
    } on MemberApiException catch (e) {
      throw PasswordChangeException(
        e.message,
        isCurrentPasswordWrong: e.code == 'CURRENT_PASSWORD_MISMATCH',
      );
    }
  }

  @override
  Future<bool> withdraw(SettingsAccount account, {String? password}) async {
    if (account.isGuest) {
      await _delete(_guestApi, null);
      return true;
    }

    final Map<String, String> proof;
    switch (account.loginMethod) {
      case LoginMethod.local:
        if (password == null || password.isEmpty) {
          throw const SettingsException('비밀번호를 입력해 주세요.');
        }
        proof = {'password': password};
      case LoginMethod.kakao:
        final token = await _reauth(_kakao.login);
        if (token == null) return false; // 취소
        proof = {'kakaoAccessToken': token};
      case LoginMethod.google:
        final token = await _reauth(_google.login);
        if (token == null) return false; // 취소
        proof = {'googleIdToken': token};
      case null:
        throw const SettingsException(
          '로그인 정보를 확인하지 못했어요. 로그아웃한 뒤 다시 로그인해서 탈퇴해 주세요.',
        );
    }
    await _delete(_api, proof);
    return true;
  }

  /// 카카오·구글로 한 번 더 로그인해서 본인 확인용 토큰을 받아요.
  Future<String?> _reauth(Future<String?> Function() login) async {
    try {
      return await login();
    } on GoogleLoginUnavailableException catch (e) {
      throw SettingsException(e.message);
    } catch (_) {
      throw const SettingsException('본인 확인을 하지 못했어요. 다시 시도해 주세요.');
    }
  }

  /// DELETE /members/me 후, 서버가 지운 계정의 토큰을 기기에서도 지워요.
  Future<void> _delete(MemberApi api, Map<String, String>? proof) async {
    try {
      await api.request('DELETE', mePath, data: proof);
    } on MemberApiException catch (e) {
      throw SettingsException(e.message);
    }
    await api.tokens.clearTokens();
  }
}
