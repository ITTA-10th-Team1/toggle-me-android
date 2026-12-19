import 'dart:math';

import 'package:web/web.dart' as web;

import 'kakao_web_auth.dart';

/// 웹용: 카카오 인가 코드 받기 (https://developers.kakao.com/docs/latest/ko/kakaologin/rest-api)
class PlatformKakaoWebAuth implements KakaoWebAuth {
  /// 카카오 REST API 키 (서버가 인가 코드를 바꿀 때 쓰는 키와 같아야 해요)
  /// 코드에 직접 쓰지 않고 dart_defines.json / Vercel 환경 변수로 넣어요.
  static const _restApiKey = String.fromEnvironment('KAKAO_REST_API_KEY');

  static const _stateKey = 'toggleme.accountDelete.kakaoState';
  static const _tokenKey = 'toggleme.accountDelete.accessToken';

  /// web/delete-account/index.html과 같은 이름이어야 해요.
  static const _returnKey = 'toggleme.accountDelete.kakaoReturn';

  /// 카카오에서 돌아오는 주소. web/delete-account/index.html이 Flutter 화면으로 넘겨줘요.
  static const callbackPath = '/delete-account';

  web.Storage get _storage => web.window.sessionStorage;

  @override
  bool get isAvailable => _restApiKey.isNotEmpty;

  @override
  String get redirectUri => '${Uri.base.origin}$callbackPath';

  @override
  void authorize(KakaoDeleteStep step) {
    // state: 다른 사이트가 만든 주소로 들어온 게 아닌지 확인하는 값 (무작위 + 단계)
    final state = '${step.name}.${_randomHex(16)}';
    _storage.setItem(_stateKey, state);
    final url = Uri.https('kauth.kakao.com', '/oauth/authorize', {
      'client_id': _restApiKey,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'state': state,
    });
    web.window.location.assign(url.toString());
  }

  @override
  KakaoDeleteStep? consumeState(String? state) {
    final saved = _storage.getItem(_stateKey);
    _storage.removeItem(_stateKey);
    if (state == null || saved == null || state != saved) return null;
    final stepName = state.split('.').first;
    for (final step in KakaoDeleteStep.values) {
      if (step.name == stepName) return step;
    }
    return null;
  }

  @override
  void keepAccessToken(String accessToken) =>
      _storage.setItem(_tokenKey, accessToken);

  @override
  String? takeAccessToken() {
    final token = _storage.getItem(_tokenKey);
    _storage.removeItem(_tokenKey);
    return token;
  }

  @override
  Map<String, String>? takeReturn() {
    final search = _storage.getItem(_returnKey);
    _storage.removeItem(_returnKey);
    if (search == null || search.isEmpty) return null;
    final query = Uri.splitQueryString(
      search.startsWith('?') ? search.substring(1) : search,
    );
    return query.isEmpty ? null : query;
  }

  @override
  void clear() {
    _storage.removeItem(_stateKey);
    _storage.removeItem(_tokenKey);
  }

  static String _randomHex(int bytes) {
    final random = Random.secure();
    return List.generate(
      bytes,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
