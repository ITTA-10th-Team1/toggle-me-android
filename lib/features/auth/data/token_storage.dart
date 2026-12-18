import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models/login_method.dart';

/// 로그인 토큰을 기기의 안전한 저장소에 보관하는 담당.
/// (Android: 암호화 저장소, iOS: 키체인)
///
/// 토큰 갱신·로그아웃 요청은 lib/core/network/member_api.dart가 해요.
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage(),
      _keyPrefix = '';

  TokenStorage.guest({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage(),
      _keyPrefix = 'guest.';

  static const accessTokenKey = 'accessToken';
  static const refreshTokenKey = 'refreshToken';
  static const loginMethodKey = 'loginMethod';

  final FlutterSecureStorage _storage;
  final String _keyPrefix;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: '$_keyPrefix$accessTokenKey', value: accessToken);
    await _storage.write(
      key: '$_keyPrefix$refreshTokenKey',
      value: refreshToken,
    );
  }

  Future<String?> getAccessToken() async {
    return _storage.read(key: '$_keyPrefix$accessTokenKey');
  }

  Future<String?> getRefreshToken() async {
    return _storage.read(key: '$_keyPrefix$refreshTokenKey');
  }

  /// 어떤 방식으로 로그인했는지 저장해요. (설정 화면에서 써요)
  Future<void> saveLoginMethod(LoginMethod method) async {
    await _storage.write(
      key: '$_keyPrefix$loginMethodKey',
      value: method.storageValue,
    );
  }

  /// 저장된 로그인 방식. 이 기능이 생기기 전에 로그인했으면 null이에요.
  Future<LoginMethod?> getLoginMethod() async {
    return LoginMethod.fromStorage(
      await _storage.read(key: '$_keyPrefix$loginMethodKey'),
    );
  }

  /// 로그아웃·탈퇴·토큰 만료 때 불러요. 로그인 방식도 같이 지워요.
  Future<void> clearTokens() async {
    await _storage.delete(key: '$_keyPrefix$accessTokenKey');
    await _storage.delete(key: '$_keyPrefix$refreshTokenKey');
    await _storage.delete(key: '$_keyPrefix$loginMethodKey');
  }
}
