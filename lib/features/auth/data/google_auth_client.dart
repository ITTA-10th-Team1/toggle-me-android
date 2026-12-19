import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// 구글 SDK로 로그인해서 '구글 ID 토큰'을 받아오는 담당.
/// (우리 서비스 토큰이 아니에요. 이 토큰을 서버에 보내면 서버가 우리 토큰을 줘요.)
class GoogleAuthClient {
  /// 구글 콘솔의 **웹용** 클라이언트 ID. 서버의 GOOGLE_CLIENT_IDS에도 같은 값이 있어야 해요.
  /// 코드에 직접 쓰지 않고 dart_defines.json으로 넣어요. (git에 안 올라감)
  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static bool _initialized = false;

  /// 구글 로그인 후 구글 ID 토큰을 돌려줘요.
  /// 사용자가 취소하면 null을 돌려줘요. (카카오와 같은 규칙: 오류 메시지 없음)
  Future<String?> login() async {
    // TODO(ios): iOS용 클라이언트 ID와 Info.plist 설정을 받으면 iOS도 열기
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw const GoogleLoginUnavailableException('이 기기에서는 구글 로그인을 준비 중이에요.');
    }
    if (_serverClientId.isEmpty) {
      throw const GoogleLoginUnavailableException(
        '구글 클라이언트 ID가 설정되지 않았어요. dart_defines.json을 확인해 주세요.',
      );
    }

    try {
      // SDK 초기화는 처음 로그인할 때 한 번만 해요. (main.dart를 고치지 않아도 돼요)
      if (!_initialized) {
        await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
        _initialized = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const GoogleLoginUnavailableException('구글 로그인 정보를 받지 못했어요.');
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      // 구글 콘솔에 패키지명·SHA-1이 잘못 등록돼도 '취소'로 와요.
      // 계정을 골랐는데 아무 일도 없으면 이 로그를 확인해요.
      debugPrint('구글 로그인 실패: ${e.code.name} ${e.description ?? ''}');
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }
}

/// 지금은 구글 로그인을 할 수 없을 때 던지는 예외. 문장은 화면에 그대로 보여줘요.
class GoogleLoginUnavailableException implements Exception {
  const GoogleLoginUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}
