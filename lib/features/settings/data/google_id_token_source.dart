import 'package:flutter/widgets.dart';

import 'google_id_token_source_stub.dart'
    if (dart.library.js_interop) 'google_id_token_source_web.dart'
    as platform;

/// 웹 회원 탈퇴에서 구글 본인 확인용 'ID 토큰'을 받아오는 담당.
///
/// 웹에서는 구글 정책상 우리 버튼 대신 구글이 그려주는 버튼을 눌러야 해요.
/// 그래서 버튼([buildButton])과 결과([idTokens])가 따로 있어요.
/// 앱·테스트에서는 아무것도 하지 않는 버전이 쓰여요. (웹 전용 코드가 앱 빌드를 깨지 않게)
abstract class GoogleIdTokenSource {
  factory GoogleIdTokenSource() = platform.PlatformGoogleIdTokenSource;

  /// 구글 버튼을 보여줄 수 있는지 (웹 + 구글 클라이언트 ID 설정됨)
  bool get isAvailable;

  /// 구글 로그인 준비. 버튼을 그리기 전에 한 번 불러요.
  Future<void> initialize();

  /// 구글 버튼으로 로그인할 때마다 ID 토큰이 들어와요.
  /// 취소하면 아무것도 오지 않고, 실패하면 오류가 와요.
  Stream<String> get idTokens;

  /// 구글이 그려주는 동그란 G 버튼
  Widget buildButton();
}
