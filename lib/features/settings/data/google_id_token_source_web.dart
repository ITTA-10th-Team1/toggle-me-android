import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

import 'google_id_token_source.dart';

/// 웹용: 구글 로그인 버튼(Google Identity Services)으로 ID 토큰을 받아요.
class PlatformGoogleIdTokenSource implements GoogleIdTokenSource {
  /// 구글 콘솔의 웹용 클라이언트 ID (앱의 구글 로그인과 같은 값)
  /// 코드에 직접 쓰지 않고 dart_defines.json / Vercel 환경 변수로 넣어요.
  static const _clientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// 구글 SDK 준비는 한 번만 해요. (실패하면 다음에 다시 시도)
  static Future<void>? _initializing;

  @override
  bool get isAvailable => _clientId.isNotEmpty;

  @override
  Future<void> initialize() {
    return _initializing ??= GoogleSignIn.instance
        .initialize(clientId: _clientId)
        .catchError((Object error) {
          _initializing = null;
          throw error;
        });
  }

  @override
  Stream<String> get idTokens => GoogleSignIn.instance.authenticationEvents
      .map(
        (event) => switch (event) {
          GoogleSignInAuthenticationEventSignIn(:final user) =>
            user.authentication.idToken,
          _ => null,
        },
      )
      .where((token) => token != null && token.isNotEmpty)
      .cast<String>();

  @override
  Widget buildButton() => web.renderButton(
    configuration: web.GSIButtonConfiguration(
      type: web.GSIButtonType.icon,
      shape: web.GSIButtonShape.pill,
      size: web.GSIButtonSize.large,
      theme: web.GSIButtonTheme.outline,
    ),
  );
}
